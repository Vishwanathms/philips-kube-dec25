## Lab1-Details
* python + redis 
* Port: 5000
* passing the redis hostname using env 
* image: vishwacloudlab/py-redis-dec25:6
* python service type: NodePort

Note: Change the NAMESPACE according to your lab

execution
```
kubectl apply -f Lab1
```

* if you want to add the namespace
```
kubectl apply -n u16 -f Lab1
```


## Lab2-Details
* All config of Lab1
* +
* Converted it to helm chart 
* 
* Alternate image: vishwacloudlab/pythonapp:v4-var ( python port : 8000)
* Network-policy enabled -- to restrict traffic only from python-app to redis in the particular namespace

* execution
* change to the folder
```
helm install python-app .
```
* with namespace 
```
helm install python-app . -n u15
```

## Lab3-Details
* All config of Lab2
* +
* HPA -- Hotizontal pod autoscaler
* deployment is taking around 2-4 min on the eks 

## Lab4-Details
* 
* 
* 
